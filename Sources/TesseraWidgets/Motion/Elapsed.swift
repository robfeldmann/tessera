@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A running timer, for how long something has taken or, stopped, how long it took.
///
/// ```swift
/// Elapsed()
/// Elapsed(.seconds(150)).format(.clock)
/// Elapsed(stopped: .milliseconds(7_500))
/// ```
///
/// What shows is the age the timer was given, moved on by however long ago that age arrived, so
/// a running timer counts from where the program says it is. An age that is another one than
/// the last starts the count again from it; the same one leaves the count running, as does a
/// change of ``format(_:)`` or of tone. To start again from the age it has, give the timer
/// another identity: `Elapsed().id(run)`.
///
/// | Range       | ``ElapsedFormat/short`` | ``ElapsedFormat/clock`` |
/// |-------------|-------------------------|-------------------------|
/// | under 1 min | `7.5s`                  | `0:07`                  |
/// | under 1 h   | `2m 30s`                | `2:30`                  |
/// | 1 h or more | `3h 08m`                | `3:08:00`               |
///
/// It is one row, right-aligned in seven cells, in `secondary` unless a
/// ``TesseraCore/View/tone(_:)`` gives it another role. The time is rounded down to its last
/// unit and has no days. While a ``ElapsedFormat/short`` time shows tenths it changes every
/// 100 ms, otherwise every second, and all timers change together. A stopped timer asks for no
/// ticks. A timer is content, not decoration, so it counts with motion off.
///
/// A running timer counts from the age it is given, from when it is first given it. One that
/// stood and runs again, and one that leaves the screen and returns, starts again at that
/// age.
///
/// A time longer than seven cells takes the cells it needs. With less room it loses the blanks
/// before the digits, then its smaller unit (`4m`, `12s`), and then it is one cell of `…`, `~`
/// in ASCII: a time is never cut in the middle. It takes no focus and no input. The units are
/// `Wording.units`.
public struct Elapsed: KindView, StatefulView {
  package static var role: String { "elapsed" }
  package static var cells: KindCells { .drawn }
  package static var props: [KindProp<Self>] {
    [
      KindProp("age", \.age),
      KindProp("stopped", \.stopped),
      KindProp("format", \.format),
    ]
  }

  /// The milliseconds already elapsed; a negative age counts down to zero.
  package var age: Int?
  /// The milliseconds the display freezes at, which stops the timer.
  package var stopped: Int?
  /// How the time reads; ``ElapsedFormat/short`` when `nil`.
  package var format: ElapsedFormat?

  /// The count as it was last anchored, which the node keeps.
  package var viewState: ElapsedAnchor?

  public var body: some View {
    ElapsedText(
      timer: timer(anchoredAt: viewState?.arrived ?? 0), length: viewState?.length ?? 0)
  }

  /// A running timer that has run for `age`; a negative age is zero.
  public init(_ age: Duration = .zero) {
    let milliseconds = Self.milliseconds(age)
    self.age = milliseconds > 0 ? milliseconds : nil
  }

  /// A timer that stands at `stopped`, the time something took; a negative time is zero.
  public init(stopped: Duration) {
    self.stopped = Self.milliseconds(stopped)
  }

  /// A timer as a host describes one, in milliseconds: a negative `age` counts down to zero.
  @_spi(Kinds) public init(age: Int?, stopped: Int?) {
    self.age = age
    self.stopped = stopped
  }

  /// `duration` in whole milliseconds, from zero to the longest a number holds exactly.
  private static func milliseconds(_ duration: Duration) -> Int {
    let longest = Duration.milliseconds(1 << 53)
    return min(max(duration, .zero), longest).wholeMilliseconds
  }

  /// This timer reading as `format`.
  public func format(_ format: ElapsedFormat) -> Self {
    setting(\.format, format)
  }

  package func reconcile(
    _ state: inout ElapsedAnchor?, isFocused: Bool, in environment: EnvironmentValues
  ) {
    let now = environment.now.wholeMilliseconds
    let age = age ?? 0
    var anchor = state ?? ElapsedAnchor(age: age, arrived: now)
    // A timer that stood and runs again counts from the age it is given.
    if anchor.age != age || (anchor.isStopped && stopped == nil) {
      anchor = ElapsedAnchor(age: age, arrived: now)
    }
    anchor.isStopped = stopped != nil
    anchor.length = cellWidth(
      of: timer(anchoredAt: anchor.arrived).text(
        at: now, wording: environment.wording))
    state = anchor
  }

  /// Asks for the body again when the text next gets longer or shorter, which the leaf's
  /// own beats, being drawn and not laid out, cannot answer.
  package func tickRequirement(
    state: ElapsedAnchor?, in environment: EnvironmentValues
  ) -> TickRequirement {
    guard environment.surfaceKind != .described, let state,
      let instant = timer(anchoredAt: state.arrived)
        .nextChangeOfLength(after: environment.now.wholeMilliseconds)
    else {
      return .none
    }
    // The first beat of an interval as long as the instant is that instant. A single
    // instant would be one to wait for, and a running timer is never waited out.
    return .every(.milliseconds(instant))
  }

  private func timer(anchoredAt arrived: Int) -> ElapsedTimer {
    ElapsedTimer(
      age: age ?? 0, stopped: stopped, format: format ?? .short, arrived: arrived)
  }
}

/// Where an elapsed timer's count began, and how long its text was when its body was last
/// read.
package struct ElapsedAnchor: Equatable, Sendable {
  var age: Int
  /// The clock's time, in milliseconds, when `age` arrived.
  let arrived: Int
  var length = 0
  /// Whether the timer stood when its state was last reconciled.
  var isStopped = false

  init(age: Int, arrived: Int) {
    self.age = age
    self.arrived = arrived
  }
}

// MARK: - Time

extension Duration {
  /// The whole milliseconds of this duration, as a kind counts the views' clock.
  var wholeMilliseconds: Int {
    let (seconds, attoseconds) = components
    return Int(seconds) * 1_000 + Int(attoseconds / 1_000_000_000_000_000)
  }
}

/// The reading of one timer at any time of the clock, all times in milliseconds.
private struct ElapsedTimer: Equatable {
  /// The farthest an age is from zero, so that a time since never overflows it.
  private static let farthest = 1 << 53
  private static let minute = 60_000
  private static let hour = 3_600_000
  /// The times at which the text gets longer or shorter; a `clock` takes those from
  /// `10:00` on.
  private static let lengthChanges = [
    10_000, minute, 10 * minute, hour, 10 * hour, 100 * hour, 1_000 * hour, 10_000 * hour,
  ]

  let age: Int
  let stopped: Int?
  let format: ElapsedFormat
  let arrived: Int

  private var isCountdown: Bool { age < 0 }

  init(age: Int, stopped: Int?, format: ElapsedFormat, arrived: Int) {
    self.age = min(max(age, -Self.farthest), Self.farthest)
    self.stopped = stopped.map { max($0, 0) }
    self.format = format
    self.arrived = arrived
  }

  /// The time read on the last beat of `beat` milliseconds at or before `now`.
  private func time(at now: Int, beat: Int) -> Int {
    let since = max(now - now % beat - arrived, 0)
    return isCountdown ? max(-age - since, 0) : age + since
  }

  /// The time the timer shows at `now`.
  private func shown(at now: Int) -> Int {
    if let stopped {
      return stopped
    }
    guard format == .short else {
      return time(at: now, beat: 1_000)
    }
    let tenths = time(at: now, beat: 100)
    return tenths < Self.minute ? tenths : max(time(at: now, beat: 1_000), Self.minute)
  }

  /// The text of the time shown at `now`.
  func text(at now: Int, wording: Wording) -> String {
    let units = wording.units
    let time = shown(at: now)
    let seconds = time / 1_000 % 60
    switch format {
    case .clock:
      let padded = seconds < 10 ? "0\(seconds)" : "\(seconds)"
      guard time >= Self.hour else {
        return "\(time / Self.minute):\(padded)"
      }
      let minutes = time / Self.minute % 60
      return "\(time / Self.hour):\(minutes < 10 ? "0" : "")\(minutes):\(padded)"
    case .short:
      if time < Self.minute {
        let tenths = Wording.number(
          "\(seconds)", fraction: "\(time / 100 % 10)", point: wording.decimalSeparator)
        return "\(tenths)\(units.second)"
      }
      if time < Self.hour {
        return
          "\(time / Self.minute)\(units.minute) \(seconds < 10 ? "0" : "")\(seconds)\(units.second)"
      }
      let minutes = time / Self.minute % 60
      return
        "\(time / Self.hour)\(units.hour) \(minutes < 10 ? "0" : "")\(minutes)\(units.minute)"
    }
  }

  /// The text without its smaller unit, or `nil` for a `clock`, which has none to drop.
  func shortText(at now: Int, wording: Wording) -> String? {
    let units = wording.units
    guard format == .short else {
      return nil
    }
    let time = shown(at: now)
    if time < Self.minute {
      return "\(time / 1_000)\(units.second)"
    }
    return time < Self.hour
      ? "\(time / Self.minute)\(units.minute)" : "\(time / Self.hour)\(units.hour)"
  }

  /// When the text is to be drawn again after `now`: on the next beat of the unit shown,
  /// and not at all once it stands still.
  func beat(at now: Int) -> TickRequirement {
    guard stopped == nil else {
      return .none
    }
    let tenths = format == .short ? time(at: now, beat: 100) : Self.minute + 1_000
    // A countdown that shows its last value stays there.
    if isCountdown, shown(at: now) < (format == .short ? 100 : 1_000) {
      return .none
    }
    // A countdown reads tenths from a second before the minute, to pass it on time.
    let isFast = tenths < Self.minute + (isCountdown ? 1_000 : 0)
    return .every(.milliseconds(isFast ? 100 : 1_000))
  }

  /// The first instant after `now` at which the text is longer or shorter, or `nil` when it
  /// never is.
  func nextChangeOfLength(after now: Int) -> Int? {
    guard stopped == nil else {
      return nil
    }
    let time = shown(at: now)
    let changes = Self.lengthChanges[(format == .short ? 0 : 2)...]
    // A count up reaches the next change; a countdown falls below the last one it passed.
    guard
      let change = isCountdown
        ? changes.last(where: { $0 <= time }) : changes.first(where: { $0 > time })
    else {
      return nil
    }
    let beat = format == .short && change <= Self.minute ? 100 : 1_000
    let since = isCountdown ? -age - change + 1 : change - age
    let earliest = arrived + since
    return (earliest + beat - 1) / beat * beat
  }
}

// MARK: - Drawing

/// The time of one timer, right-aligned, and drawn again on each beat it changes.
private struct ElapsedText: Equatable, _TickingLeaf {
  typealias Body = Never

  /// The cells a time takes however short it is, so what stands beside it does not move.
  private static let width = 7

  let timer: ElapsedTimer
  /// The cells of the time when the timer's body was last read: a change of it has the
  /// time laid out again.
  let length: Int

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    let now = environment.now.wholeMilliseconds
    let room = proposal.width ?? Int.max
    let wording = environment.wording
    let length = cellWidth(of: timer.text(at: now, wording: wording))
    let columns =
      if room >= max(Self.width, length) {
        max(Self.width, length)
      } else if room >= length {
        length
      } else if let short = timer.shortText(at: now, wording: wording).map(
        cellWidth(of:)),
        room >= short
      {
        short
      } else {
        1
      }
    return TerminalSize(columns: columns, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let now = environment.now.wholeMilliseconds
    let columns = region.bounds.size.columns
    let wording = environment.wording
    var text = timer.text(at: now, wording: wording)
    if cellWidth(of: text) > columns {
      if let short = timer.shortText(at: now, wording: wording),
        cellWidth(of: short) <= columns
      {
        text = short
      } else {
        text = environment.charset.truncationMark
      }
    }
    let role = environment.commonProps.tone?.role ?? .secondary
    let width = min(cellWidth(of: text), columns)
    // Word by word, so the blank between two units takes no colour.
    region.writeWords(
      text,
      at: TerminalPosition(column: columns - width, row: 0),
      style: environment.styleRoles[role])
  }

  func tickRequirement(
    state: Void, size: TerminalSize, environment: EnvironmentValues
  ) -> TickRequirement {
    environment.surfaceKind == .described
      ? .none : timer.beat(at: environment.now.wholeMilliseconds)
  }
}
